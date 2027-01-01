extends RefCounted
const FONT = preload("res://fonts/HarborSC.ttf")
# 原件上的署名和短句。只给下笔的那一小段，不给菜单、正文或未校过的动态文案做回退。
const PENCIL=preload("res://fonts/QuayPencil.ttf")
const LEI=preload("res://fonts/LeiMarks.ttf")
const MILO=preload("res://fonts/MiloMarks.ttf")
const ALBUM=preload("res://fonts/AlbumMarks.ttf")
const INK := Color("0e1114")
const DEEP := Color("07090c")
const RULE := Color("b3bdb32e")
const PAPER := Color("e4e0d7")
const FOCUS := Color("f3efe5")
const SOFT := Color("c0c1b9")
const DISABLED := Color("929894")
const MINT := Color("b8c8c2")
const GOLD := Color("d5bf99")
const RUST := Color("dba69a")
const RED := Color("a24539")
const SHEET := Color("c6bfb0")
const PEN := Color("272926")
# 浅纸印字。正文用油墨黑，蓝黑是能改写的数与签收，红褐只给明确损失、短缺与拒收。
enum Ink {TEXT, INFO, ACTION, WARNING, DISABLED}
const PRINT_NORMAL:=[Color("202521"),Color("323632"),Color("102e39"),Color("581c14"),Color("41443f")]
const PRINT_DEEP:=[Color("111514"),Color("1f2422"),Color("0c2731"),Color("531a14"),Color("3a3f3b")]
const SAFE := Rect2(56,44,1488,812)
# 同类字始终按用途定号。选择只变墨色与纸上的短线。
const TITLE := 26
const ITEM := 24
const TAB := 20
const LINE_ITEM := 20
const SPEECH := 24
const READING := 24
const REPLY := 22
const BODY := 22
const ACTION := 24
const CAPTION := 18
static var large := false
static var deep := false
static var hints := true
static var reduced := false

static func print_ink(role:Ink=Ink.TEXT)->Color:
	return PRINT_DEEP[role] if deep else PRINT_NORMAL[role]

static func shadow(tint:Color)->Color:
	# 暗字落在浅纸上，第二道黑边会堵住宋体的小笔画。
	if tint.get_luminance()<.5: return Color.TRANSPARENT
	return Color("0507099b") if deep else Color("05070979")

static func money(value:int,sign:=false)->String:
	var n:=str(absi(value))
	var i:=n.length()-3
	while i>0:
		n=n.insert(i,",")
		i-=3
	return ("−" if value<0 else ("+" if sign and value>0 else ""))+n+" G"

static func px(value: int) -> int:
	return roundi(value * 1.5) if large else value

# Native Controls inherit the same palette as the hand-painted surfaces.
# Explicit sizes in custom layouts are final pixel sizes, never scaled twice.
static var _themes := {}
static func controls() -> Theme:
	if _themes.has(large): return _themes[large]
	var style:=Theme.new()
	style.default_font=FONT
	style.default_font_size=px(BODY)
	for type in ["Label","Button","CheckButton","OptionButton","LineEdit","TextEdit","RichTextLabel"]:
		style.set_color("font_color",type,PAPER)
		style.set_color("font_disabled_color",type,DISABLED)
		for state in ["font_hover_color","font_focus_color","font_pressed_color"]:
			style.set_color(state,type,FOCUS)
	for type in ["Button","CheckButton","OptionButton"]:
		for state in ["normal","disabled"]: style.set_stylebox(state,type,StyleBoxEmpty.new())
		style.set_stylebox("hover",type,box(Color(PAPER,.038)))
		style.set_stylebox("pressed",type,box(Color(PAPER,.085)))
		var mark:=StyleBoxLine.new()
		mark.color=FOCUS
		mark.thickness=2
		mark.vertical=true
		mark.grow_begin=-13
		mark.grow_end=-13
		style.set_stylebox("focus",type,mark)
	_themes[large]=style
	return style

# Project-wide fallback also covers new CanvasLayers, subwindows and popups.
static func apply_defaults() -> void:
	var project:=ThemeDB.get_project_theme()
	if project:
		project.merge_with(controls())

static var _vignettes := {}
static var _rubbing: Texture2D
static var _story: Font
static var _display: Font
static var _print_face:Font

# 与正文同一套字模。印单的数字列需要齐位，去掉故事行的额外字距。
static func print_face()->Font:
	if not _print_face:
		var face:=FontVariation.new()
		face.base_font=preload("res://fonts/HarborSerifSC.ttf")
		face.fallbacks=[FONT]
		face.variation_embolden=.018
		_print_face=face
	return _print_face

static func print_on(l:Label,role:Ink=Ink.TEXT)->Label:
	l.add_theme_font_override("font",print_face())
	l.add_theme_color_override("font_color",print_ink(role))
	l.add_theme_color_override("font_shadow_color",Color.TRANSPARENT)
	return l

static func display() -> Font:
	if not _display:
		var type:=FontVariation.new()
		type.base_font=preload("res://fonts/QuayStencil.ttf")
		type.fallbacks=[story(),FONT]
		type.variation_embolden=.018
		type.spacing_glyph=1
		_display=type
	return _display

## Fixed book face and metrics in desktop and web builds.
static func story() -> Font:
	if not _story:
		var face := FontVariation.new()
		face.base_font = preload("res://fonts/HarborSerifSC.ttf")
		face.fallbacks = [FONT]
		face.spacing_glyph = 1
		_story = face
	return _story

## Resolve the book face and build the brush once, before the first
## counter transition. No theme I/O or texture generation on a dialogue click.
static func prepare() -> void:
	if not _story:
		story().get_string_size("雾港杂货铺", HORIZONTAL_ALIGNMENT_LEFT, -1, 27)
	_brush()

static func _brush() -> Texture2D:
	if not _rubbing:
		var img := Image.create(324,112,false,Image.FORMAT_RGBA8)
		var rng := RandomNumberGenerator.new()
		rng.seed = 1472
		for y in 112:
			var stroke := rng.randf_range(0.0,4.0) + 1.2 * cos(0.23*y)
			var band := 0.014 * sin(y*0.17) + 0.007*cos(y*0.47)
			for x in 324:
				var dx := minf(x,323-x)-stroke
				var dy := minf(y,111-y) + 0.6*sin(x*0.086) + rng.randf_range(-1,1)
				var fade := smoothstep(-1.0,7.0,dx) * smoothstep(-0.5,3.6,dy)
				var value := 0.032 + (rng.randf_range(0,0.019) + band)*(1.0-.77*fade)
				img.set_pixel(x,y,Color(value,value+0.004,value+0.009,fade))
		_rubbing = ImageTexture.create_from_image(img)
	return _rubbing

## Stable carbon texture. Slight wear stays at the edges, away from glyphs.
static func carbon(c: CanvasItem, area: Rect2, opacity := 0.89) -> void:
	# Preserve the original brush ends at any aspect ratio.
	var inset := Vector2(minf(24,area.size.x*.21),minf(16,area.size.y*.24))
	var src := [Vector2.ZERO,Vector2(16,10),Vector2(308,102),Vector2(324,112)]
	var dst := [area.position,area.position+inset,area.end-inset,area.end]
	var texture := _brush()
	if deep and opacity >= .7: opacity = maxf(opacity,.988)
	for i in 3:
		for j in 3:
			var uv := Rect2(src[i].x,src[j].y,src[i+1].x-src[i].x,src[j+1].y-src[j].y)
			var dest := Rect2(dst[i].x,dst[j].y,dst[i+1].x-dst[i].x,dst[j+1].y-dst[j].y)
			c.draw_texture_rect_region(texture,dest,uv,Color(1,1,1,opacity))

const CASE=preload("res://art/silver_tide.png")
# The rim and the backing are a single painted surface. Corners keep their aspect
# when dragging or resizing a window. Only the quiet parts of the inlay stretch.
static func rim(c:CanvasItem,rect:Rect2) -> void:
	var side:=clampf(minf(rect.size.x,rect.size.y)*.125,28,57)
	var r:=rect.grow(7)
	if r.size.x<2.*side or r.size.y<2.*side: return
	var uv:=[0.,316.,938.,1254.]
	var edges:=[r.position,r.position+Vector2.ONE*side,r.end-Vector2.ONE*side,r.end]
	for row in 3:
		for col in 3:
			var size:=Vector2(edges[col+1].x-edges[col].x,edges[row+1].y-edges[row].y)
			var dest:=Rect2(Vector2(edges[col].x,edges[row].y),size)
			var sample:=Rect2(uv[col],uv[row],uv[col+1]-uv[col],uv[row+1]-uv[row])
			var tint:=Color(.84,.9,.94,.96 if deep else .88) if row==1 and col==1 else Color(.79,.85,.86,.95)
			c.draw_texture_rect_region(CASE,dest,sample,tint)

static func keycap(fill:Color,stroke:Color,pressed:=false)->StyleBoxFlat:
	var style:=box(fill)
	style.border_color=stroke
	style.border_width_bottom=1 if pressed else 2
	style.corner_radius_top_left=7
	style.corner_radius_bottom_right=7
	style.set_content_margin_all(0.)
	return style

static func action_bar(c:CanvasItem,area:Rect2,hot:bool,press:=false)->void:
	# One clipped band of light. Arrows are reserved for changing a value or page.
	var r:=area.grow(-4.)
	if not r.has_area(): return
	var light:=PAPER if not hot else Color("efebdc")
	var alpha:=.045 if press else (.09 if hot else .024)
	var mid:=r.get_center()
	var edge:=minf(40.,r.size.x*.22)
	var stops:=[r.position.x,r.position.x+edge,r.end.x-edge,r.end.x]
	var weights:=[0.,alpha,alpha,0.]
	for i in 3:
		var a:=Vector2(stops[i],r.position.y)
		var b:=Vector2(stops[i+1],r.end.y)
		var left:=Color(light,weights[i])
		var right:=Color(light,weights[i+1])
		c.draw_polygon(PackedVector2Array([a,Vector2(b.x,a.y),b,Vector2(a.x,b.y)]),PackedColorArray([left,right,right,left]))
	if hot:
		var width:=minf(31.,r.size.x*.31)
		var y:=r.position.y+1. if press else r.end.y-1.
		c.draw_line(Vector2(mid.x-width,y),Vector2(mid.x+width,y),light,2.,true)

static func pointer(c: CanvasItem, at: Vector2, colour: Color, r := 5.0) -> void:
	c.draw_colored_polygon(PackedVector2Array([at+Vector2(-r,-r*1.25),
		at+Vector2(r,0),at+Vector2(-r,r*1.25)]),colour)

## A local pool of shade follows the text, leaving the counter and actors in focus.
static func shade(c: CanvasItem, area: Rect2, anchor: Vector2, opacity := 0.92) -> void:
	if not _vignettes.has(anchor):
		# An off-centre anchor has four different distances to its edges.
		# Normalize each independently so interior edges end at zero alpha.
		var mask := Image.create(80,80,false,Image.FORMAT_RGBA8)
		for y in 80:
			var dy := _distance(y/79.0,anchor.y)
			for x in 80:
				var dx := _distance(x/79.0,anchor.x)
				var alpha := (1.0-smoothstep(0.17,1,dx))*(1.0-smoothstep(0.17,1,dy))
				mask.set_pixel(x,y,Color(DEEP,alpha))
		_vignettes[anchor] = ImageTexture.create_from_image(mask)
	c.draw_texture_rect(_vignettes[anchor],area,false,Color(1,1,1,opacity))

static func _distance(value: float, center: float) -> float:
	var extent := center if value<center else 1.0-center
	return absf(value-center)/maxf(0.0001,extent)

static func box(fill: Color, line := Color.TRANSPARENT, width := 0, radius := 0) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = fill
	b.set_corner_radius_all(radius)
	b.border_color = line
	b.set_border_width_all(width)
	return b

static func label(parent: Node, value: String, rect: Rect2, sz := 0, tint := PAPER, align := 0) -> Label:
	if sz==0: sz=px(BODY)
	var l := Label.new()
	parent.add_child(l)
	l.text = value
	l.add_theme_font_override("font",FONT)
	l.add_theme_font_size_override("font_size",sz)
	l.add_theme_color_override("font_color",tint)
	l.add_theme_color_override("font_shadow_color",shadow(tint))
	l.add_theme_constant_override("shadow_offset_y",1)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.horizontal_alignment = align
	l.position = rect.position
	l.size = rect.size
	return l

static func button(parent: Node, title: String, rect: Rect2, call: Callable, accent := false, sz := 0) -> Button:
	if sz==0: sz=px(ACTION if accent else BODY)
	var b := Button.new()
	parent.add_child(b)
	b.text = title
	b.add_theme_font_override("font",story() if accent else FONT)
	b.add_theme_font_size_override("font_size",sz)
	for state in ["normal","disabled","focus"]:
		b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	if title!="" and title!="×":
		if accent:
			for state in ["normal","pressed","hover"]:
				b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
			b.draw.connect(func():
				if not b.disabled and not b.get_meta("custom_focus",false):
					action_bar(b,Rect2(Vector2.ZERO,b.size),b.is_hovered() or b.has_focus(),b.button_pressed))
		else:
			b.add_theme_stylebox_override("hover",box(Color(MINT,.075)))
			b.add_theme_stylebox_override("pressed",box(Color(DEEP,.46)))
	b.add_theme_color_override("font_color",Color("e2e1d7") if accent else PAPER)
	b.add_theme_color_override("font_disabled_color",DISABLED)
	for state in ["font_hover_color","font_focus_color","font_pressed_color"]:
		b.add_theme_color_override(state,Color("fffaf0") if accent else FOCUS)
	b.set_meta("primary",accent)
	b.draw.connect(func():
		if b.disabled or b.get_meta("custom_focus",false) or not b.has_focus(): return
		if accent: return
		var middle:=b.size.y*.5
		var width:=b.get_theme_font("font").get_string_size(b.text,0,-1,b.get_theme_font_size("font_size")).x
		if b.size.x-width>=34 and b.alignment==HORIZONTAL_ALIGNMENT_CENTER and b.text!="":
			pointer(b,Vector2(maxf(8.,(b.size.x-width)*.5-13.),middle),FOCUS,3.9)
		else:
			b.draw_line(Vector2(3,middle-9),Vector2(3,middle+9),MINT,2.6,true))
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.position = rect.position
	b.size = rect.size
	b.pressed.connect(func():
		if b.is_visible_in_tree() and not b.disabled and call.is_valid(): call.call())
	return b

static func text(c: CanvasItem, value: String, x: float, y: float, sz: int, tint := PAPER, width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var shade_color:=shadow(tint)
	if shade_color.a>0: c.draw_string(FONT,Vector2(x,y+1),value,align,width,sz,shade_color)
	c.draw_string(FONT,Vector2(x,y),value,align,width,sz,tint)

## Draw a physical control at its hit rectangle. Keep the verb and shortcut
## separate so hiding keys recovers the whole width for the verb.
static func tool(c:CanvasItem,r:Rect2,caption:String,key:String,selected:bool,hover:bool) -> void:
	var hint:=key if hints else ""
	var size_px:=px(20)
	var key_px:=px(CAPTION)
	var name_w:=FONT.get_string_size(caption,0,-1,size_px).x
	var hint_w:=FONT.get_string_size(hint,0,-1,key_px).x
	var space:=11. if hint!="" else 0.
	if name_w+space+hint_w>r.size.x-5:
		hint=""
		space=0.
		hint_w=0.
	var at:=r.get_center()-Vector2((name_w+space+hint_w)*.5,0)
	if hover: c.draw_rect(r,Color(PAPER,.04))
	text(c,caption,at.x,at.y+size_px*.36,size_px,FOCUS if hover or selected else PAPER)
	if hint!="": text(c,hint,at.x+name_w+space,at.y+key_px*.36,key_px,SOFT)
	if selected:
		var x:=r.get_center().x
		c.draw_line(Vector2(x-20,r.end.y-4),Vector2(x+20,r.end.y-4),PAPER,2.5,true)

static func stamp(c: CanvasItem, kind: String, p: Vector2, tint := GOLD, radius := 16.0, hour := 0) -> void:
	c.draw_set_transform(p,0,Vector2.ONE*radius/16)
	match kind:
		"beacon":
			c.draw_colored_polygon(PackedVector2Array([Vector2(-7,10),Vector2(-4,-3),Vector2(4,-3),Vector2(7,10)]),tint)
			c.draw_line(Vector2(-5,-1),Vector2(5,-1),INK,2)
			c.draw_line(Vector2(-9,-6),Vector2(9,-6),tint,2.5)
			c.draw_circle(Vector2(0,-10),2.8,tint)
			for sign_x in [-1,1]:
				c.draw_line(Vector2(6*sign_x,-10),Vector2(15*sign_x,-13),tint,1.8,true)
				c.draw_line(Vector2(6*sign_x,-10),Vector2(15*sign_x,-9),tint,1.8,true)
			for j in 3:
				var x := -15+j*10
				c.draw_polyline(PackedVector2Array([Vector2(x,14),Vector2(x+5,12),Vector2(x+10,14)]),tint,2,true)
		"bag":
			c.draw_arc(Vector2(0,-9),5,PI,TAU,20,tint,2.5,true)
			c.draw_rect(Rect2(-12,-8,24,21),tint,false,2.5)
			c.draw_line(Vector2(-12,0),Vector2(12,0),tint,2)
			c.draw_rect(Rect2(-3,-3,6,7),tint)
			c.draw_line(Vector2(-8,9),Vector2(8,9),tint,1.5)
		"coin":
			c.draw_set_transform(p,-0.25,Vector2.ONE*radius/16)
			c.draw_polyline(PackedVector2Array([Vector2(-16,-8),Vector2(16,-8),Vector2(16,-3),
				Vector2(13,0),Vector2(16,3),Vector2(16,8),Vector2(-16,8),Vector2(-16,3),
				Vector2(-13,0),Vector2(-16,-3),Vector2(-16,-8)]),tint,1.6,true)
			c.draw_rect(Rect2(-11,-5,18,10),tint)
			for y in [-5,-1,3]: c.draw_line(Vector2(10,y),Vector2(10,y+2),tint,1)
		"can":
			c.draw_polyline(PackedVector2Array([Vector2(-10,-11),Vector2(-10,12),Vector2(-5,14),
				Vector2(5,14),Vector2(10,12),Vector2(10,-11)]),tint,1.6,true)
			for y in [-11,9]:
				c.draw_polyline(PackedVector2Array([Vector2(-10,y),Vector2(-5,y+2),Vector2(5,y+2),Vector2(10,y)]),tint,1.5,true)
			c.draw_polyline(PackedVector2Array([Vector2(-10,-11),Vector2(-5,-14),Vector2(5,-14),Vector2(10,-11)]),tint,1.5,true)
			for y in [-6,-3,0,3,6]: c.draw_line(Vector2(-10,y),Vector2(-4,y+2),tint,1.2,true)
		"overview","follow":
			for n in 4:
				c.draw_set_transform(p,n*PI/2,Vector2.ONE*radius/16)
				c.draw_polyline(PackedVector2Array([Vector2(5,12),Vector2(14,12),Vector2(14,4)]),tint,2,true)
			c.draw_set_transform(p,0,Vector2.ONE*radius/16)
			if kind=="overview":
				for y in [-5,0,5]: c.draw_line(Vector2(-8,y),Vector2(8,y),tint,2,true)
			else: c.draw_circle(Vector2.ZERO,4,tint)
		"eye","blind":
			for direction in [-1,1]:
				c.draw_polyline(PackedVector2Array([Vector2(-15,0),Vector2(-8,6*direction),Vector2(0,8*direction),
					Vector2(8,6*direction),Vector2(15,0)]),tint,2,true)
			c.draw_circle(Vector2.ZERO,4,tint)
			if kind=="blind": c.draw_line(Vector2(-11,-11),Vector2(11,11),tint,2.5,true)
		"clock":
			c.draw_arc(Vector2.ZERO,15,0,TAU,48,tint,1.2,true)
			for n in 12:
				var u := Vector2.UP.rotated(n*PI/6)
				c.draw_line(u*12.3,u*14.5,tint,1.15,true)
			c.draw_polyline(PackedVector2Array([Vector2(0,-10),Vector2.ZERO,Vector2.UP.rotated(hour*PI/6)*7]),tint,1.5,true)
			c.draw_circle(Vector2.ZERO,1.5,tint)
		"moon":
			c.draw_circle(Vector2.ZERO,12,tint)
			c.draw_circle(Vector2(6,-5),11,INK)
		"sun":
			c.draw_circle(Vector2.ZERO,7,tint)
			for j in 8:
				var u := Vector2.RIGHT.rotated(j*PI/4)
				c.draw_line(u*10,u*15,tint,2,true)
		"pressure":
			c.draw_arc(Vector2.ZERO,14,PI*0.72,PI*2.28,30,tint,2.5,true)
			c.draw_line(Vector2(0,2),Vector2(6,-7),tint,3,true)
			c.draw_circle(Vector2(0,2),3,tint)
		"heart":
			c.draw_circle(Vector2(-6,-4),7,tint)
			c.draw_circle(Vector2(6,-4),7,tint)
			c.draw_colored_polygon(PackedVector2Array([Vector2(-13,-3),Vector2(13,-3),Vector2(0,13)]),tint)
	c.draw_set_transform(Vector2.ZERO,0)

static func folio(c: CanvasItem, rect: Rect2) -> void:
	var dark: bool = "deep_ink" in c and c.deep_ink
	carbon(c,rect.grow(13),.99 if dark else .89)
