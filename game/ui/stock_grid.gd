extends RefCounted
## The pack, counter and delivery windows share the same grid and silhouette.
const T=preload("res://ui/theme.gd")
const Charcoal=preload("res://ui/charcoal.gd")
const CELL:=65
static var _surfaces:={}

static func surface(dark:bool) -> StyleBoxFlat:
	if not _surfaces.has(dark):
		var style:=StyleBoxFlat.new()
		style.bg_color=Color(T.DEEP,.84 if dark else .49)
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
	Charcoal.paper(c,area,Color("272f32") if dark else Color("384043"))
	var grid_colour:=Color(Charcoal.SHEET,.34 if dark else .29)
	for col in dims.x+1:
		var pos:=area.position+Vector2(col*step,0)
		Charcoal.line(c,pos,pos+Vector2(0,area.size.y),grid_colour,1.15)
	for row in dims.y+1:
		var pos:=area.position+Vector2(0,row*step)
		Charcoal.line(c,pos,pos+Vector2(area.size.x,0),grid_colour,1.15)

const FIND_INK:=[Color("cacdc3"),Color("77bd91"),Color("78b5dc"),Color("bf97da"),Color("f0bf60"),Color("ff7868")]

static func footprint(c:CanvasItem,origin:Vector2,cells:Array[Vector2i],step:int,active:bool,item:Dictionary={}) -> void:
	var fill:=Color("c1c7c5") if active else Color("969f9f")
	var rank:=preload("res://raid/find_grade.gd").rank_of(item)
	var ink:Color=FIND_INK[rank]
	if rank>0: fill=fill.lerp(ink,.54 if rank>=4 else .32)
	for cell in cells:
		var pos:=origin+Vector2(cell)*step
		var block:=Rect2(pos,Vector2.ONE*step).grow(-1)
		Charcoal.paper(c,block,fill)
		for side in [Vector2i.RIGHT,Vector2i.DOWN]:
			if cells.has(cell+side):
				var joint:=pos+Vector2(side)*(step-2)
				var size:=Vector2(4,step) if side==Vector2i.RIGHT else Vector2(step,4)
				c.draw_rect(Rect2(joint,size),fill.darkened(.10))
	outline(c,origin,cells,Color(Charcoal.INK,1. if active else .54),step,3.25 if active else 1.2)
	if rank>0:
		outline(c,origin,cells,ink.darkened(.32 if active else .15),step,2.7 if rank>=4 else 1.85)
		var edge:=origin+Vector2(cells[0])*step+Vector2(6,step-6)
		for n in rank:
			var base:=edge+Vector2(3+n*5,0)
			Charcoal.line(c,base,base+Vector2(2,-5),Charcoal.INK,2.2)
	if active:
		var mark:=origin+Vector2(cells[0])*step+Vector2(7,7)
		Charcoal.line(c,mark,mark+Vector2(18,0),Charcoal.INK,2.)
		Charcoal.line(c,mark,mark+Vector2(0,13),Charcoal.INK,2.)

static func light(active:bool,focused:bool) -> float:
	return .93 if focused and not active else 1.

static func selected(c:CanvasItem,origin:Vector2,step:int) -> void:
	var center:=origin+Vector2(step-12,12)
	c.draw_circle(center,9.,Charcoal.SHEET,true,-1,true)
	Charcoal.line(c,center+Vector2(-6,0),center+Vector2(-1,4),Charcoal.INK,2.6)
	Charcoal.line(c,center+Vector2(-1,4),center+Vector2(7,-6),Charcoal.INK,2.6)

# 数量靠右下，对比底与货物分开，白色包装上也能读。
static func quantity(c:CanvasItem,origin:Vector2,step:int,count:int,picked:=0) -> void:
	if count<=1: return
	var caption:="%d/%d"%[picked,count] if picked else "×%d"%count
	var px:=T.px(16)
	if T.FONT.get_string_size(caption,0,-1,px).x>step-6 and picked: caption=str(picked)
	while px>14 and T.FONT.get_string_size(caption,0,-1,px).x>step-6: px-=1
	var w:=T.FONT.get_string_size(caption,0,-1,px).x+6
	var pos:=origin+Vector2(step-w-1,step-px-6)
	c.draw_rect(Rect2(pos,Vector2(w,px+5)),Color(T.INK,.90))
	c.draw_string(T.FONT,pos+Vector2(3,px),caption,0,w,px,T.PAPER)

static func outline(c:CanvasItem, origin: Vector2,cells: Array[Vector2i],tone: Color,step:int,weight:=2.0) -> void:
	for offset in cells:
		var center:=origin+Vector2(offset)*step+Vector2.ONE*step/2
		for d: Vector2i in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
			if cells.has(offset+d): continue
			var mid:=center+Vector2(d)*(step*0.5-3)
			var normal:=Vector2i(d.y,-d.x)
			var a:=_span(cells,offset,d,-normal,step)
			var b:=_span(cells,offset,d,normal,step)
			Charcoal.line(c,mid-Vector2(normal)*a,mid+Vector2(normal)*b,tone,weight)


static func _span(cells: Array[Vector2i], origin: Vector2i, side: Vector2i,
		along: Vector2i, step: int) -> float:
	# Continue into an inside corner by the same inset used for a free edge.
	if not cells.has(origin + along):
		return step * 0.5 - 3
	return step * 0.5 + 3 if cells.has(origin + along + side) else step * 0.5
