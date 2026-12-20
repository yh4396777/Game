extends RefCounted
## A postal satchel seen from the packing table. The mouth and brass stops
## rotate with the delivery method. Props use the same transform as Grid.cells.
const Q=preload("res://shop/parcel.gd")
const Grid=preload("res://pack/grid.gd")
const T=preload("res://ui/theme.gd")
const Icons=preload("res://ui/icons.gd")
const CREAM=Color("dcc494")
const PATINA=Color("53736c")
const RUST=Color("a24b35")
const METAL=Color("937447")
const SEAM=Color("c1aa7e")
const BLACK=Color("242220")
const SHADE=Color("090807ad")
static var weave:Texture2D

static func _fabric() -> Texture2D:
	if weave: return weave
	var image:=Image.create(120,120,false,Image.FORMAT_RGBA8)
	var rng:=RandomNumberGenerator.new()
	rng.seed=8369
	for x in 120:
		for y in 120:
			var value:=rng.randf_range(.23,.58)-(.16 if (x+y)%4==0 else 0.)
			image.set_pixel(x,y,Color(value,value,value,.23))
	weave=ImageTexture.create_from_image(image)
	return weave

static func _round(c:Control,r:Rect2,dye:Color,radius:int,edge:=Color.TRANSPARENT) -> void:
	c.draw_style_box(T.box(dye,edge,int(edge.a>0)*2,radius),r)

static func _stud(c:Control,at:Vector2) -> void:
	c.draw_circle(at+Vector2(0,2),8,SHADE)
	c.draw_circle(at,7,METAL)
	c.draw_circle(at,4,Color("503c27"))
	c.draw_arc(at,6,-2.6,-.7,12,CREAM,1.4,true)

static func bag(c:Control,center:Vector2,dir:Vector2i) -> void:
	var turn:=Vector2.UP.angle_to(Vector2(dir))
	c.draw_set_transform(center,turn)
	_round(c,Rect2(-307,-302,630,631),Color("02040595"),62)
	for x in [-264,204]:
		_round(c,Rect2(x,-333,60,127),Color("302b24"),15,METAL)
		_round(c,Rect2(x+7,-319,46,88),Color("53392d"),7)
	_round(c,Rect2(-312,-310,624,618),Color("201b17"),42)
	_round(c,Rect2(-309,-309,618,608),Color("504134"),46,Color("76604c"))
	_round(c,Rect2(-301,-299,602,590),Color("425753"),39)
	c.draw_texture_rect(_fabric(),Rect2(-290,-282,580,547),true)
	for x in [-287,287]:
		c.draw_dashed_line(Vector2(x,-253),Vector2(x,260),Color(SEAM,.62),1.4,6)
		c.draw_line(Vector2(x+4,-220),Vector2(x+4,229),Color("111a1855"),2)
	for y in [-259,283]:
		c.draw_dashed_line(Vector2(-255,y),Vector2(255,y),Color(SEAM,.62),1.4,6)
	_round(c,Rect2(-264,-264,528,528),Color("171916"),16,Color("826a4d"))
	c.draw_rect(Rect2(-250,-250,500,500),Color("303b37"))
	c.draw_texture_rect(_fabric(),Rect2(-250,-250,500,500),true)
	for x in [-304,246]:
		for y in [-295,222]:
			_round(c,Rect2(x,y,58,70),Color("5d3c2b"),14,Color("221f19"))
			c.draw_dashed_line(Vector2(x+7,y+5),Vector2(x+7,y+65),Color(SEAM,.68),1.,5)
			_stud(c,Vector2(x+29,y+35))
	for edge in 12:
		c.draw_rect(Rect2(-250,-250,500,500).grow(-edge*2),Color("0e1210",.32*(1.-edge/12.)),false,2)
	c.draw_line(Vector2(-250,-249),Vector2(250,-249),Color("070b09ab"),4)
	for y in range(1,5):
		var pad:=y*100-250
		c.draw_dashed_line(Vector2(-250,pad),Vector2(250,pad),Color(SEAM,.52),1.3,7)
		c.draw_dashed_line(Vector2(pad,-250),Vector2(pad,250),Color(SEAM,.52),1.3,7)
	# Side gussets are deeper than the neck and cannot be pulled straight out.
	for x in [-250,150]:
		c.draw_rect(Rect2(x,-250,100,500),Color("0d171964"))
		_round(c,Rect2(x-7,-274,114,31),Color("422b1c"),5,METAL)
		c.draw_dashed_line(Vector2(x,-260),Vector2(x+100,-260),CREAM,2,5)
	_round(c,Rect2(-150,-282,300,32),Color("101512"),6)
	c.draw_line(Vector2(-150,-251),Vector2(150,-251),T.GOLD,3)
	for x in range(-142,148,8):
		c.draw_rect(Rect2(x,-281,5,7),METAL)
	for x in [-150,150]: _stud(c,Vector2(x,-269))
	for x in [-50,0,50]:
		c.draw_polyline(PackedVector2Array([Vector2(x-10,-286),Vector2(x,-296),Vector2(x+10,-286)]),T.GOLD,2,true)
	c.draw_set_transform(Vector2.ZERO)

static func _strips(c:Control,w:float) -> void:
	for n in 4:
		c.draw_rect(Rect2(15,46+n*10,(w-36)*(1.0-.12*(n%2)),3),Color(BLACK,.44))

static func _picture(c:Control) -> void:
	# Seen from behind, the three figures watch the last ferry pass the pier.
	c.draw_rect(Rect2(6,5,188,190),Color("d6c6a9"))
	c.draw_rect(Rect2(15,13,169,154),Color("aca286"))
	c.draw_circle(Vector2(143,48),19,Color("e2d6b3"))
	c.draw_rect(Rect2(15,72,169,95),Color("777566"))
	for j in 7:
		c.draw_line(Vector2(144-j*2,76+j*3),Vector2(154+j*2,76+j*3),CREAM,1)
	c.draw_colored_polygon(PackedVector2Array([Vector2(65,64),Vector2(128,65),Vector2(124,72),Vector2(71,72)]),Color("4c4c40"))
	for r in [Rect2(78,58,40,6),Rect2(84,53,24,5),Rect2(103,46,6,7),Rect2(88,44,1,10)]:
		c.draw_rect(r,Color("58584c"))
	for n in 6: c.draw_rect(Rect2(80+6*n,60,3,2),CREAM)
	for i in 3:
		var head:Vector2=[Vector2(56,90),Vector2(139,82),Vector2(93,117)][i]
		var dye:Color=[Color("353b39"),Color("504c42"),Color("968569")][i]
		var width:float=25 if i==2 else 36
		c.draw_colored_polygon(PackedVector2Array([head+Vector2(-9,11),head+Vector2(-width+5,21),
			Vector2(head.x-width,167),Vector2(head.x+width,167),head+Vector2(width-5,22),head+Vector2(8,11)]),dye)
		c.draw_circle(head,12 if i==2 else 15,Color("292a27"))
		if i==0: c.draw_circle(head+Vector2(-7,12),8,Color("292a27"))
		if i==2: c.draw_arc(head+Vector2(0,4),12,0,PI,12,CREAM,2,true)
		c.draw_arc(head,13 if i==2 else 17,1.,2.2,9,Color("504933"),3,true)
		c.draw_line(head+Vector2(-width*.7,23),head+Vector2(-width*.72,43),Color("18191352"),3,true)
	c.draw_polyline(PackedVector2Array([Vector2(46,121),Vector2(67,146),Vector2(96,141)]),Color("444c49"),12,true)
	c.draw_texture_rect(_fabric(),Rect2(15,13,169,154),true,Color(1,1,1,.6))
	c.draw_line(Vector2(148,9),Vector2(169,160),Color("ffeec64c"),1.2,true)
	c.draw_arc(Vector2(140,185),16,2.5,5.5,20,RUST,2,true)

static func _lunch(c:Control) -> void:
	_round(c,Rect2(5,3,90,292),Color("876a4b"),13,BLACK)
	_round(c,Rect2(12,9,75,276),Color("a2845f"),9,CREAM)
	c.draw_texture_rect(_fabric(),Rect2(10,8,78,277),true)
	for x in [25,37]:
		c.draw_line(Vector2(x,21),Vector2(x+4,279),BLACK,7,true)
		c.draw_line(Vector2(x-2,22),Vector2(x+2,279),CREAM,4,true)
	c.draw_rect(Rect2(4,128,92,14),RUST)
	c.draw_rect(Rect2(3,132,93,3),Color("de8455"))
	_round(c,Rect2(99,4,96,93),Color("a9b4a3"),12,Color("486257"))
	c.draw_circle(Vector2(147,49),34,Color("e5d6ac"))
	c.draw_circle(Vector2(147,49),14,RUST)
	c.draw_circle(Vector2(142,42),5,Color("da8a69"))

static func _custom(c:Control,id:String) -> void:
	match id:
		"family": _picture(c)
		"lunch": _lunch(c)
		"ticket","card","map","slip":
			var w:=200 if id=="ticket" else 300
			c.draw_rect(Rect2(4,5,w-8,90),CREAM if id!="map" else Color("a2aea0"))
			c.draw_rect(Rect2(4,5,w-8,15),PATINA if id=="ticket" else RUST)
			c.draw_rect(Rect2(84,20,w-160,75),Color("c2a370"))
			c.draw_rect(Rect2(17,29,49,10),BLACK)
			_strips(c,w-60)
			c.draw_dashed_line(Vector2(w-62,4),Vector2(w-62,91),BLACK,1.5,5)
			c.draw_arc(Vector2(w-36,50),19,0,TAU,23,RUST,3,true)
			c.draw_line(Vector2(w-51,62),Vector2(w-21,39),RUST,4,true)
		"lining","base","foam":
			var color:Color={"lining":Color("806069"),"base":Color("926b50"),"foam":Color("b5a680")}[id]
			var offsets:=Grid.cells(Q.GOODS[id][1])
			for cell in offsets:
				var corner:=Vector2(cell)*100
				c.draw_rect(Rect2(corner+Vector2.ONE*2,Vector2(96,96)),color)
				c.draw_texture_rect(_fabric(),Rect2(corner+Vector2.ONE*2,Vector2(96,96)),true)
				for d in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.UP]:
					var middle:=corner+Vector2(50,50)+Vector2(d)*46
					var edge:=Vector2(d).orthogonal()*45
					if cell+d in offsets: c.draw_line(middle-edge,middle+edge,color,14)
					else: c.draw_dashed_line(middle-edge,middle+edge,CREAM,2,7)
		"tag":
			_round(c,Rect2(5,5,90,90),METAL,9,CREAM)
			for pos in [Vector2(21,21),Vector2(79,79)]: _stud(c,pos)
			c.draw_line(Vector2(26,50),Vector2(74,50),BLACK,5)

static func prop(c:Control,id:String,at:Vector2,rot:int,unit:float) -> void:
	var shape:String=Q.GOODS[id][1]
	var size:=Vector2(Grid.bounds(shape))
	var center:=at+Vector2(Grid.bounds(shape,rot))*unit*.5
	for cell in Grid.cells(shape,rot):
		c.draw_rect(Rect2(at+Vector2(cell)*unit+Vector2(.03,.06)*unit,Vector2.ONE*unit*.96),SHADE)
	var catalog:Dictionary={"ship":"glass_ship","box":"musicbox","tide":"craft","seal":"seal"}
	if catalog.has(id):
		Icons.draw_item(c,catalog[id],Rect2(center-size*unit*.5,size*unit),Color.WHITE,bool(rot&4),rot%4)
		return
	var angle:=PI*.5*(rot%4)
	var scale:=Vector2(-1 if rot&4 else 1,1)*unit*.01
	c.draw_set_transform(center-(size*50*scale).rotated(angle),angle,scale)
	_custom(c,id)
	c.draw_set_transform(Vector2.ZERO)
