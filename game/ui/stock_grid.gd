extends RefCounted
## The pack, counter and delivery windows share the same grid and silhouette.
const T=preload("res://ui/theme.gd")
const CELL:=65
static var _surfaces:={}

static func surface(dark:bool) -> StyleBoxFlat:
	if not _surfaces.has(dark):
		var style:=StyleBoxFlat.new()
		style.bg_color=Color("071114ce") if dark else Color("06111486")
		style.shadow_size=6
		style.shadow_color=Color("02030684")
		_surfaces[dark]=style
	return _surfaces[dark]

static func scale_factor(c:CanvasItem) -> float:
	return maxf(.01,c.get_viewport_transform().get_scale().x)

# Snap both sides of a stroke after applying the viewport stretch. Rectangles
# have no antialiased half-pixel edges and remain uniform on fractional scales.
static func rule(c:CanvasItem, scale_px:float, a: Vector2, b: Vector2, tone: Color, weight := 1.0) -> void:
	var start := (a.min(b) * scale_px).round()
	var extent := (a.max(b) * scale_px).round() - start
	var width := maxf(1.0, roundf(weight * scale_px))
	if a.x == b.x:
		start.x -= floorf(width * 0.5)
		extent.x = width
	else:
		start.y -= floorf(width * 0.5)
		extent.y = width
	c.draw_rect(Rect2(start / scale_px, extent / scale_px), tone)


static func background(c:CanvasItem,area:Rect2,dims:Vector2i,step:int,dark:bool) -> void:
	var scale_px:=scale_factor(c)
	c.draw_style_box(surface(dark),area)
	var grid_colour:=Color(T.MINT,.25 if dark else .135)
	for col in dims.x+1:
		var pos:=area.position+Vector2(col*step,0)
		rule(c,scale_px,pos,pos+Vector2(0,area.size.y),grid_colour)
	for row in dims.y+1:
		var pos:=area.position+Vector2(0,row*step)
		rule(c,scale_px,pos,pos+Vector2(area.size.x,0),grid_colour)
	for row in range(1,dims.y):
		for col in range(1,dims.x):
			var joint:=area.position+Vector2(col,row)*step
			c.draw_circle(joint,1.3,Color(T.MINT,.39),true,-1,true)

static func footprint(c:CanvasItem,origin:Vector2,cells:Array[Vector2i],step:int,active:bool) -> void:
	var fill:=Color("254340") if active else Color("102125")
	for cell in cells:
		var pos:=origin+Vector2(cell)*step
		var block:=Rect2(pos,Vector2.ONE*step).grow(-1)
		c.draw_rect(block,fill)
		for side in [Vector2i.RIGHT,Vector2i.DOWN]:
			if cells.has(cell+side): c.draw_rect(Rect2(block.position+Vector2(side)*step/2.0,block.size),fill)
	if active: outline(c,origin,cells,Color("a2d3c2"),step,1.65)

static func light(active:bool,focused:bool) -> float:
	return 1.08 if active else (.83 if focused else .95)

static func selected(c:CanvasItem,origin:Vector2,step:int) -> void:
	var center:=origin+Vector2(step-10,10)
	c.draw_circle(center,6.,T.PAPER)
	c.draw_circle(center,3.,T.INK)

static func outline(c:CanvasItem, origin: Vector2,cells: Array[Vector2i],tone: Color,step:int,weight:=2.0) -> void:
	var scale_px:=scale_factor(c)
	for offset in cells:
		var center:=origin+Vector2(offset)*step+Vector2.ONE*step/2
		for d: Vector2i in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
			if cells.has(offset+d): continue
			var mid:=center+Vector2(d)*(step*0.5-3)
			var normal:=Vector2i(d.y,-d.x)
			var a:=_span(cells,offset,d,-normal,step)
			var b:=_span(cells,offset,d,normal,step)
			rule(c,scale_px,mid-Vector2(normal)*a,mid+Vector2(normal)*b,tone,weight)


static func _span(cells: Array[Vector2i], origin: Vector2i, side: Vector2i,
		along: Vector2i, step: int) -> float:
	# Continue into an inside corner by the same inset used for a free edge.
	if not cells.has(origin + along):
		return step * 0.5 - 3
	return step * 0.5 + 3 if cells.has(origin + along + side) else step * 0.5
