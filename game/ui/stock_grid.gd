extends RefCounted
## The pack, counter and delivery windows share the same grid and silhouette.
const T=preload("res://ui/theme.gd")
const Charcoal=preload("res://ui/charcoal.gd")
const OILCLOTH=preload("res://art/oilcloth.png")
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


# 拉链、折角和上下沿不随背包格数增宽。拉开窗口时只展平中间的布。
static func bag(c:CanvasItem,box:Rect2,grid:Rect2,dark:bool) -> void:
	var margin:=clampf((box.size.x-grid.size.x)*.5+5.,26.,41.)
	var shell:=box.grow_individual(7,minf(54.,box.position.y),7,13)
	var src:=[Vector2.ZERO,Vector2(152,199),Vector2(1248,962),OILCLOTH.get_size()]
	var dst:=[shell.position,Vector2(shell.position.x+margin,box.position.y+18),
		Vector2(shell.end.x-margin,box.end.y-31),shell.end]
	for shadow in [true,false]:
		for i in 3:
			for j in 3:
				var patch:=Rect2(src[i].x,src[j].y,src[i+1].x-src[i].x,src[j+1].y-src[j].y)
				var target:=Rect2(dst[i].x,dst[j].y,dst[i+1].x-dst[i].x,dst[j+1].y-dst[j].y)
				var tint:=Color(1.26,1.18,1.06)
				if i==1 and j==1:
					tint=Color("a6b0b9") if dark else Color(1.08,1.16,1.26)
				if shadow:
					target.position+=Vector2(4,9)
					tint=Color("050709a0")
				c.draw_texture_rect_region(OILCLOTH,target,patch,tint)

static func lining(c:CanvasItem,area:Rect2,tint:Color) -> void:
	c.draw_texture_rect_region(OILCLOTH,area,Rect2(141,185,1116,775),tint)

static func background(c:CanvasItem,area:Rect2,dims:Vector2i,step:int,dark:bool,lined:=false) -> void:
	if not lined: Charcoal.paper(c,area,Color("20272a") if dark else Color("333d40"))
	var grid_colour:=Color(Charcoal.SHEET,.38 if dark else .24)
	# 缝线下的压槽。沿格线展开，使用缩放后的格距，不能压到窗边的拉链。
	if lined:
		for col in dims.x+1:
			var pos:=area.position+Vector2(col*step-1.,0)
			c.draw_line(pos,pos+Vector2(0,area.size.y),Color("050c1450"),2.,true)
		for row in dims.y+1:
			var pos:=area.position+Vector2(0,row*step-1.)
			c.draw_line(pos,pos+Vector2(area.size.x,0),Color("050c1450"),2.,true)
	for col in dims.x+1:
		var pos:=area.position+Vector2(col*step,0)
		Charcoal.line(c,pos,pos+Vector2(0,area.size.y),grid_colour,1.15)
	for row in dims.y+1:
		var pos:=area.position+Vector2(0,row*step)
		Charcoal.line(c,pos,pos+Vector2(area.size.x,0),grid_colour,1.15)
		if lined:
			for col in dims.x+1:
				var stitch:=pos+Vector2(col*step,0)
				c.draw_line(stitch-Vector2(1.8,-1.4),stitch+Vector2(1.8,-1.4),Color("101619bd"),3.1,true)
				c.draw_line(stitch-Vector2(1.8,-1.4),stitch+Vector2(1.8,-1.4),Color(T.PAPER,.62),1.5,true)

static func footprint(c:CanvasItem,origin:Vector2,cells:Array[Vector2i],step:int,active:bool,item:Dictionary={}) -> void:
	var fill:=Color("c9c2a439") if active else Color("b2c4c50c")
	var rank:=preload("res://raid/find_grade.gd").rank_of(item)
	for cell in cells:
		var pos:=origin+Vector2(cell)*step
		var block:=Rect2(pos,Vector2.ONE*step)
		c.draw_rect(block,fill)
		if rank>0: Charcoal.grain(c,block,clampi(rank-2,0,3),Color(Charcoal.SHEET,.06+rank*.02))
	if active or cells.size()>1:
		outline(c,origin,cells,Color(T.PAPER,.55 if active else .19),step,1.6 if active else 1.)
	if rank>0:
		var edge:=origin+Vector2(cells[0])*step+Vector2(6,step-6)
		for n in rank:
			var base:=edge+Vector2(3+n*5,0)
			Charcoal.line(c,base,base+Vector2(2,-5),T.PAPER,2.)
	if active:
		for cell in cells:
			for sx in [-1,1]:
				if cell+Vector2i(sx,0) in cells: continue
				for sy in [-1,1]:
					if cell+Vector2i(0,sy) in cells: continue
					var corner:=origin+(Vector2(cell)+Vector2.ONE*.5)*step+Vector2(sx,sy)*(step*.5-3.)
					Charcoal.line(c,corner,corner-Vector2(12*sx,0),T.GOLD,2.8)
					Charcoal.line(c,corner,corner-Vector2(0,12*sy),T.GOLD,2.8)

static func imprint(c:CanvasItem,origin:Vector2,cells:Array[Vector2i],step:int)->void:
	for cell in cells:
		var spot:=Rect2(origin+Vector2(cell)*step,Vector2.ONE*step).grow(-5.)
		c.draw_rect(spot,Color("111a22a0"))
		Charcoal.grain(c,spot,1,Color(Charcoal.SHEET,.24))
	outline(c,origin,cells,Color(Charcoal.SHEET,.59),step,1.1)

static func light(active:bool,focused:bool) -> float:
	return 1.12 if active else (1. if focused else 1.04)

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
	if T.FONT.get_string_size(caption,0,-1,px).x>step-6: caption=caption.trim_prefix("×")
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
