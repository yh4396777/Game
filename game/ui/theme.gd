extends RefCounted
const FONT = preload("res://fonts/HarborSC.ttf")
const INK := Color("101115")
const DEEP := Color("050608")
const RULE := Color("afb6b731")
const PAPER := Color("e4dfd4")
const SOFT := Color("b3b5b0")
const MINT := Color("b1c7bb")
const GOLD := Color("d5b477")
const RUST := Color("ff9b88")
const RED := Color("af5242")
static var _vignettes := {}
static var _rubbing: Texture2D
static var _story: Font

## Use a local book face for dialogue where available. Web and systems without
## a Chinese serif have the same bundled CJK fallback and fixed line budget.
static func story() -> Font:
	if not _story:
		var face := FontVariation.new()
		face.base_font = FONT
		if not OS.has_feature("web"):
			var fonts := OS.get_system_fonts()
			for family in ["FangSong","仿宋","STFangsong","华文仿宋","SimSun","宋体","Noto Serif CJK SC","Songti SC"]:
				if family in fonts:
					var system := SystemFont.new()
					system.font_names = PackedStringArray([family])
					system.font_weight = 400
					system.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
					system.fallbacks = [FONT]
					face.base_font = system
					break
		face.spacing_glyph = 2
		_story = face
	return _story

## Resolve the installed face and build the brush once, before the first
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
	for i in 3:
		for j in 3:
			var uv := Rect2(src[i].x,src[j].y,src[i+1].x-src[i].x,src[j+1].y-src[j].y)
			var dest := Rect2(dst[i].x,dst[j].y,dst[i+1].x-dst[i].x,dst[j+1].y-dst[j].y)
			c.draw_texture_rect_region(texture,dest,uv,Color(1,1,1,opacity))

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

static func box(fill: Color, line := Color.TRANSPARENT, width := 0, radius := 4) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = fill
	b.set_corner_radius_all(radius)
	b.border_color = line
	b.set_border_width_all(width)
	return b

# Keep the book face in dialogue, ledger and commands. Measurements use the
# actual font so short columns can fall back to the narrower bundled digits.
static func face(value: String, width: float, px: int) -> Font:
	var book:=story()
	if width>0. and book.get_string_size(value,0,-1,px).x>width: return FONT
	return book

static func label(parent: Node, value: String, rect: Rect2, sz := 24, tint := PAPER, align := 0) -> Label:
	var l := Label.new()
	parent.add_child(l)
	l.text = value
	l.add_theme_font_override("font",face(value,rect.size.x,sz))
	l.add_theme_font_size_override("font_size",sz)
	l.add_theme_color_override("font_color",tint)
	l.add_theme_color_override("font_shadow_color", Color("030506dc"))
	l.add_theme_constant_override("shadow_offset_y",2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.horizontal_alignment = align
	l.position = rect.position
	l.size = rect.size
	return l

static func button(parent: Node, title: String, rect: Rect2, call: Callable, accent := false, sz := 22) -> Button:
	var b := Button.new()
	parent.add_child(b)
	b.text = title
	b.add_theme_font_override("font",face(title,rect.size.x-8.,sz))
	b.add_theme_font_size_override("font_size",sz)
	b.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	b.add_theme_stylebox_override("hover",box(Color("e4e5e212"),Color.TRANSPARENT,0,0))
	b.add_theme_stylebox_override("pressed",box(Color("ffffff29"),Color.TRANSPARENT,0,0))
	var focus := box(Color("bcbbaf18"),Color.TRANSPARENT,0,0)
	focus.border_color = PAPER
	focus.border_width_left = 3
	b.add_theme_stylebox_override("focus",focus)
	b.add_theme_color_override("font_color",PAPER)
	b.add_theme_color_override("font_hover_color",Color.WHITE)
	b.add_theme_color_override("font_pressed_color",RUST)
	b.add_theme_color_override("font_focus_color",Color.WHITE)
	b.add_theme_color_override("font_outline_color",Color("05070877"))
	b.add_theme_constant_override("outline_size",0)
	if accent:
		b.add_theme_color_override("font_color",PAPER)
		b.draw.connect(func():
			var width := b.get_theme_font("font").get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x
			var start := (b.size.x-width)*0.5
			if start>=22.0: pointer(b,Vector2(start-13,b.size.y*0.51),PAPER if b.has_focus() else SOFT))
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.position = rect.position
	b.size = rect.size
	b.pressed.connect(call)
	return b

static func text(c: CanvasItem, value: String, x: float, y: float, sz: int, tint := PAPER, width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	c.draw_string(FONT,Vector2(x+1,y+2),value,align,width,sz,Color("030405cc"))
	c.draw_string(FONT,Vector2(x,y),value,align,width,sz,tint)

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
