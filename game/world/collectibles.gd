extends Node2D
## Shared silhouettes in the section view, close-up bedroom, shop and catalog.
const Items = preload("res://shop/decor.gd")
const T = preload("res://ui/theme.gd")
const BLACK := Color("101215")
const METAL := Color("575853")
const BRASS := Color("c49d61")
const WOOD := Color("623c2b")
const RED := Color("863f33")
const COPPER := Color("a97650")
const LIGHT := Color("e0d2b5")
var s
var tick := -1
var scope := "section"
var chosen := ""
var at := Vector2i.ZERO
var facing := 1
var frames := {}

func sync(map) -> void:
	s=map.s
	var enabled: bool=not s.away() and (chosen!="" or not s.installs.get("decor",{}).is_empty())
	visible=enabled
	if not enabled: return
	var now:=floori(map.phase*14.)
	if now!=tick or frames!=s.installs.get("decor",{}):
		tick=now
		frames=s.installs.get("decor",{}).duplicate(true)
		var dim:=smoothstep(13.,22.,s.day.hour)
		self_modulate=Color(.87,.87,.86).lerp(Color(.49,.61,.72),dim)
		queue_redraw()

func _draw() -> void:
	if not s or s.away(): return
	for id: String in frames:
		var row: Dictionary = frames[id]
		if row.level<0 or chosen==id: continue
		var rect:=Items.box(id,row.x,row.level)
		if scope=="bedroom":
			if row.level!=3 or row.x>924: continue
			rect.position.y-=8.
		if scope=="counter":
			if row.level!=1 or row.x>520: continue
			rect.position-=Vector2(331,476 if Items.ITEMS[id][4] else 398)
		paint(self,id,rect,tick/14.,row.dir,s.day.hour)
	if chosen=="": return
	var invalid := Items.fit(s,chosen,at.x,at.y)!=""
	var box := Items.box(chosen,at.x,at.y)
	var hue:=T.RUST if invalid else T.PAPER
	paint(self,chosen,box,tick/14.,facing,s.day.hour)
	for corner in [box.position-Vector2(4,4),box.end+Vector2(4,4)]:
		var d := 11 if corner.x<box.position.x else -11
		draw_polyline(PackedVector2Array([corner+Vector2(d,0),corner,corner+Vector2(0,d)]),hue,2,true)
	if invalid: draw_line(box.position,box.end,hue,2,true)
	for span: Vector2 in Items.spans(chosen,at.y):
		draw_line(Vector2(span.x,box.end.y+4),Vector2(span.y,box.end.y+4),Color(T.SOFT,.61),1)

static func _board(c: CanvasItem, r: Rect2, hue: Color) -> void:
	c.draw_rect(r,hue)
	if r.size.x>5. and r.size.y>3.:
		# Carry grain from the same painted timber and steel as the fixtures.
		var timber:=hue.r>hue.b*1.1
		var source:=Rect2(72,528,164,43) if timber else Rect2(465,471,163,114)
		c.draw_texture_rect_region(preload("res://art/fixtures.png"),r,source,Color(hue.lightened(.34),.66))
		var dim:=Color("06081087")
		c.draw_polygon(PackedVector2Array([r.position,Vector2(r.end.x,r.position.y),r.end,Vector2(r.position.x,r.end.y)]),PackedColorArray([Color("f9d89b18"),Color("100d0b22"),dim,Color("0608105f")]))
	c.draw_rect(Rect2(r.position,Vector2(r.size.x,.9)),hue.lightened(.29))
	c.draw_rect(Rect2(r.position,Vector2(1,r.size.y)),hue.lightened(.14))
	c.draw_rect(Rect2(r.position.x,r.end.y-1.3,r.size.x,1.3),hue.darkened(.59))
	c.draw_rect(Rect2(r.end.x-1.7,r.position.y,1.7,r.size.y),hue.darkened(.43))
	for i in int(r.size.x*.18):
		var p:=r.position+Vector2(fposmod(i*13.09,r.size.x),fposmod(i*i*.703,r.size.y))
		c.draw_line(p,p+Vector2(1.2,.17),Color(LIGHT,.11),.44)

static func _stand(c: CanvasItem, width: int, height: int) -> void:
	var y:=height-22
	for x in [4,width-7]:
		_board(c,Rect2(x,y,3,22),WOOD.darkened(.26))
	_board(c,Rect2(0,y,width,4),WOOD)
	_board(c,Rect2(3,y+4,width-6,10),WOOD.darkened(.17))
	c.draw_circle(Vector2(width*.5,y+9),1.2,BRASS)

static func _tube(c: CanvasItem,rect: Rect2,t: float) -> void:
	c.draw_rect(rect,Color("415054"))
	for i in 11:
		var y: float=rect.position.y+rect.size.y*(i+.4)/11.
		c.draw_line(Vector2(rect.position.x+1,y),Vector2(rect.end.x-1,y),Color("becccc",.09+.067*sin(t*9.+float(i)*1.3)),.78)
	c.draw_line(rect.position+Vector2(3,3),rect.position+rect.size*.4,Color("dee7d52b"),1.4,true)
	var point := rect.get_center()+Vector2(sin(t*1.8),sin(t*2.9))*(rect.size-Vector2.ONE*8)*.5
	c.draw_circle(point,1.39,Color("edd3a6"))

static func paint(c: CanvasItem,id: String,box: Rect2,t: float,dir:=1,hour:=7) -> void:
	var def: Array=Items.ITEMS[id]
	var w:int=def[2]
	var h:int=def[3]
	var factor:=box.size/Vector2(w,h)
	c.draw_set_transform(box.position+Vector2(box.size.x if dir==-1 else 0.,0),0.,factor*Vector2(dir,1))
	if def[4]: c.draw_rect(Rect2(1,2,w+1,h+1),Color("03040788"))
	else:
		for i in 4: c.draw_rect(Rect2(1-i,h-1,w+i*2,1.3+i*.51),Color("03040747"))
	match id:
		"arcade":
			_board(c,Rect2(6,0,43,94),Color("482a23"))
			_board(c,Rect2(3,0,45,14),RED)
			for i in 4:
				var x:=11+8*i
				c.draw_polyline(PackedVector2Array([Vector2(x-3,10),Vector2(x+1,5),Vector2(x+4,10)]),BRASS,1.5,true)
			_board(c,Rect2(7,14,39,31),BLACK)
			_tube(c,Rect2(11,17,31,24),t)
			_board(c,Rect2(0,45,48,6),METAL)
			_board(c,Rect2(5,52,41,42),BLACK)
			c.draw_line(Vector2(16,46),Vector2(14,39),BRASS,1.5)
			c.draw_circle(Vector2(14,39),2.8,RED)
			for i in 3: c.draw_circle(Vector2(26+i*5,45),1.8,BRASS if i==1 else RED)
			_board(c,Rect2(19,59,14,15),METAL)
			c.draw_rect(Rect2(25,61,2,6),BLACK)
			c.draw_rect(Rect2(23,69,6,3),RED)
			_board(c,Rect2(5,90,43,6),BLACK)
		"vinyl":
			_stand(c,w,h)
			_board(c,Rect2(3,0,45,17),WOOD.darkened(.34))
			_board(c,Rect2(2,14,47,8),WOOD)
			var record := PackedVector2Array()
			for i in 32: record.append(Vector2(20+16*cos(i*TAU/32),14+3.6*sin(i*TAU/32)))
			c.draw_colored_polygon(record,BLACK)
			c.draw_polyline(record,Color("807b7a"),.58,true)
			c.draw_line(Vector2(16,14),Vector2(24,14),RED,2)
			c.draw_circle(Vector2(20+cos(t*3)*12,14+sin(t*3)*2.8),.65,LIGHT)
			c.draw_polyline(PackedVector2Array([Vector2(43,15),Vector2(43,8),Vector2(30,12)]),BRASS,1.7,true)
			c.draw_circle(Vector2(41,19),1.5,BRASS)
		"poster":
			_board(c,Rect2(0,0,w,h),Color("a89571"))
			c.draw_rect(Rect2(3,3,35,46),Color("211d1c"))
			c.draw_circle(Vector2(20,22),14,RED)
			for i in 10:
				var y:=14+i*2
				c.draw_line(Vector2(6,y),Vector2(34,y),Color("261b186c"),.84)
			c.draw_colored_polygon(PackedVector2Array([Vector2(24,6),Vector2(10,26),Vector2(20,24),Vector2(11,42),Vector2(32,18),Vector2(22,20)]),LIGHT)
			for i in 6: c.draw_rect(Rect2(7+i*5,43,3,4),BRASS)
			for x in [3,38]: c.draw_circle(Vector2(x,2),1,METAL)
		"neon":
			for i in 6: c.draw_rect(Rect2(-i,-i,w+2*i,h+2*i),Color("da755509"))
			_board(c,Rect2(0,0,w,h),Color("191918"))
			var line := PackedVector2Array([Vector2(9,17),Vector2(16,17),Vector2(16,8),Vector2(29,8),Vector2(29,17),Vector2(35,17),Vector2(27,25),Vector2(15,25),Vector2(9,17)])
			for strength in [6.,3.,1.2]:
				var a:=minf(1.,1.35/strength)
				c.draw_polyline(line,Color("ec975e",a*a),strength,true)
				for i in 3:
					var y:=10+i*7
					c.draw_line(Vector2(42,y),Vector2(67-i*4,y),Color("f0816b",a*a*(.89+.11*sin(t*3))),strength,true)
			c.draw_line(Vector2(7,29),Vector2(37,29),Color("77a1ae"),1.1)
		"clock":
			_board(c,Rect2(3,1,25,59),WOOD)
			for y in [1,28,58]: _board(c,Rect2(0,y,31,4),COPPER.darkened(.32))
			c.draw_rect(Rect2(7,32,17,25),BLACK)
			var center:=Vector2(15.5,16)
			c.draw_circle(center,11.6,BRASS)
			c.draw_circle(center,10,Color("b8ab8b"))
			for i in 12: c.draw_circle(center+Vector2.UP.rotated(i*TAU/12)*8,.73,BLACK)
			c.draw_line(center,center+Vector2.UP.rotated(hour*TAU/12)*5,BLACK,1.4,true)
			c.draw_line(center,center+Vector2.UP*7,BLACK,1.1)
			var bottom:=Vector2(15.5+sin(t*4)*4.1,50)
			c.draw_line(Vector2(15.5,32),bottom,BRASS,1.1)
			c.draw_circle(bottom,4.3,BRASS)
			c.draw_circle(bottom-Vector2(1,1),1.7,LIGHT)
		"sofa":
			for x in [9,85]: _board(c,Rect2(x,38,6,11),WOOD)
			_board(c,Rect2(5,3,90,40),Color("452a25"))
			for x in [11,50]:
				_board(c,Rect2(x,1,38,25),RED.darkened(.3))
				_board(c,Rect2(x,27,38,10),RED.darkened(.18))
				for i in 3: c.draw_circle(Vector2(x+6+i*12,12),1.4,WOOD.darkened(.4))
			for x in [0,85]:
				_board(c,Rect2(x,19,14,23),RED.darkened(.38))
				c.draw_circle(Vector2(x+7,19),7,RED.darkened(.18))
			c.draw_polyline(PackedVector2Array([Vector2(57,8),Vector2(64,24),Vector2(75,18)]),WOOD.darkened(.7),2)
			for i in 5: c.draw_line(Vector2(55+i,8+i*3),Vector2(63+i,8+i*3),COPPER,.8)
		"humidor":
			_stand(c,w,h)
			_board(c,Rect2(3,0,33,12),WOOD)
			c.draw_rect(Rect2(6,2,27,8),WOOD.darkened(.47))
			c.draw_circle(Vector2(20,6),3,BRASS)
			_board(c,Rect2(2,10,35,7),WOOD)
			for i in 7:
				c.draw_line(Vector2(7+i*4,9),Vector2(6+i*4,13),COPPER,2.5)
				c.draw_circle(Vector2(6+i*4,12),.9,BRASS)
		"crt":
			_stand(c,w,h)
			for x in [10,35]: c.draw_line(Vector2(22,14),Vector2(x,1),METAL,1.1,true)
			_board(c,Rect2(2,10,44,28),WOOD)
			_board(c,Rect2(4,13,31,22),BLACK)
			_tube(c,Rect2(6,15,27,18),t*.56)
			for y in [17,24]:
				c.draw_circle(Vector2(40,y),3.1,BLACK)
				c.draw_line(Vector2(40,y),Vector2(42,y-2),BRASS,1)
			for i in 3: c.draw_line(Vector2(37,30+i*2),Vector2(43,30+i*2),BLACK,.93)
		"monitor":
			for x in [11,50]: c.draw_line(Vector2(x,0),Vector2(x,10),METAL,2)
			_board(c,Rect2(0,8,61,41),BLACK)
			c.draw_rect(Rect2(3,11,54,33),Color("192829"))
			for i in 15:
				var y:=29+8*sin(i*.5+t)+4*sin(.09*i*t)
				c.draw_line(Vector2(9+i*3,39),Vector2(9+i*3,y),Color("73948d"),1.3)
			c.draw_line(Vector2(7,15),Vector2(24,15),BRASS,1.2)
			c.draw_circle(Vector2(55,46),1.1,BRASS)
		"bike":
			_stand(c,w,h)
			for x in [11,51]:
				var axle:=Vector2(x,20)
				c.draw_circle(axle,10,BLACK)
				for i in 8: c.draw_line(axle,axle+Vector2.UP.rotated(i*PI/4)*6.3,METAL,.64)
				c.draw_arc(axle,6,0,TAU,20,LIGHT,.73,true)
				c.draw_circle(axle,2,BRASS)
			c.draw_polyline(PackedVector2Array([Vector2(11,20),Vector2(27,19),Vector2(40,7),Vector2(51,20),Vector2(40,2),Vector2(34,2)]),COPPER,2.2,true)
			_board(c,Rect2(23,11,12,12),METAL)
			_board(c,Rect2(10,6,17,5),BLACK)
			c.draw_line(Vector2(27,8),Vector2(37,7),RED,6)
			c.draw_circle(Vector2(46,6),3,LIGHT)
			c.draw_line(Vector2(8,26),Vector2(33,24),METAL,3)
		"pet":
			var tail:=Vector2(2+sin(t*3.)*1.4,9+cos(t*2.)*3.)
			c.draw_polyline(PackedVector2Array([tail,Vector2(3,19),Vector2(10,22)]),BRASS,2.5,true)
			for x in [10,21]:
				_board(c,Rect2(x,22,4,11),METAL)
				_board(c,Rect2(x-2,30,8,3),BLACK)
			_board(c,Rect2(6,14,20,11),COPPER.darkened(.27))
			c.draw_circle(Vector2(12,19),4.2,METAL)
			c.draw_circle(Vector2(12,19),1.8,BRASS)
			for x in [19,29]: _board(c,Rect2(x,1,4,8),METAL)
			_board(c,Rect2(17,6,18,12),BRASS.darkened(.12))
			c.draw_rect(Rect2(19,8,14,7),BLACK)
			for x in [23,30]: c.draw_circle(Vector2(x,11),1.55 if fposmod(t,3.)>.2 else .39,LIGHT)
	c.draw_set_transform(Vector2.ZERO,0.)
