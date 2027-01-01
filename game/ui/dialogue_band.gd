extends RefCounted
## 面对面说话只用下沿。字幕、名字与回应按同一把尺子安放，物证留在上方。
const T=preload("res://ui/theme.gd")
const LEFT:=265
const WIDTH:=980
const EDGE:=848
const TOP:=496
const GAP:=10
static var _veil:Texture2D

# 1600×900 逻辑画布。对白行限定实际量出的墨宽，按钮和收据可以使用整栏。
static func measure()->int: return 816 if T.large else 654
static func line()->int: return T.px(36)
static func choice_h()->int: return 54 if T.large else 44
static func reply_line()->int: return T.px(32)
static func gutter(keys:bool)->int: return T.px(36) if keys else 0

static func top(rows:int,answers:=0)->int:
	return EDGE-rows*line()-(GAP+choice_h()*answers if answers else 16)

static func name_rect(y:float)->Rect2:
	return Rect2(33,y,197,line())

static func words_rect(y:float,rows:int)->Rect2:
	return Rect2(LEFT,y,WIDTH,line()*rows)

static func answer_rect(i:int,count:int)->Rect2:
	return Rect2(LEFT,EDGE-(count-i)*choice_h(),WIDTH,choice_h())

static func paint(c:CanvasItem,y:float,ink:bool)->void:
	# 只在字下压暗。左边的人、右边的抽屉和台面还看得见，不以黑条截断画面。
	if not _veil:
		var mask:=Image.create(180,64,false,Image.FORMAT_RGBA8)
		for j in 64:
			var up:=smoothstep(.02,.96,j/63.)
			for i in 180:
				var x:=i/179.
				var weight:=(.53+.47*smoothstep(0.,.1,x))*(1.-.9*smoothstep(.78,.976,x))
				mask.set_pixel(i,j,Color("05080a",up*weight))
		_veil=ImageTexture.create_from_image(mask)
	var fade:=58. if not ink else 74.
	var tint:=Color(Color.WHITE,.955 if ink else .716)
	c.draw_texture_rect_region(_veil,Rect2(0,y-fade,1600,fade),Rect2(0,0,180,63),tint)
	c.draw_texture_rect_region(_veil,Rect2(0,y,1600,900-y),Rect2(0,63,180,1),tint)

static func speaker(parent:Node,who:String,y:float)->Label:
	var name_label:=T.label(parent,who,name_rect(y),T.px(T.TAB),T.GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
	name_label.add_theme_font_override("font",T.story())
	return name_label

static func reply(parent:Control,title:String,rect:Rect2,i:int,keys:bool,act:Callable)->Button:
	var px:=T.px(T.REPLY)
	var b:=T.button(parent,"",rect,act,false,px)
	b.accessibility_name=title
	b.set_meta("custom_focus",true)
	for state in ["normal","hover","pressed","focus"]: b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	var lead:=gutter(keys and i<4)
	var words:=T.label(b,title,Rect2(lead,0,rect.size.x-lead,rect.size.y),px)
	words.add_theme_font_override("font",T.story())
	words.add_theme_constant_override("line_spacing",reply_line()-ceili(T.story().get_height(px)))
	if lead: T.label(b,str(i+1),Rect2(0,0,lead,rect.size.y),T.px(T.TAB),T.SOFT)
	b.gui_input.connect(func(ev:InputEvent):
		if ev is InputEventMouseMotion and not ev.relative.is_zero_approx() and not b.disabled: b.grab_focus())
	b.draw.connect(func():
		words.add_theme_color_override("font_color",T.FOCUS if b.has_focus() else Color("cbc9c2"))
		if b.has_focus(): T.pointer(b,Vector2(-15,rect.size.y*.5),T.FOCUS,5. if T.large else 4.))
	return b
